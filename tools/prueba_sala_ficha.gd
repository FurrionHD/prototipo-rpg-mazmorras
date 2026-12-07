# PRUEBA (SALA DUENA, tandas 2 a 4, 04/12): LA FICHA LA LLEVA LA SALA, con red de verdad (este proceso es el jugador, en el
# pueblo): comprar y equipar, forjar, la forja sin material (todo o nada), mejorar, deshacer, reparar, vender y recomprar, el
# cofre, pociones, altar, meditar, contratar, trampas. Tras cada cosa se mira que mi ficha y la de la sala son IGUALES.
# Se lanza con:  <godot> --headless --path . res://tools/prueba_sala_ficha.tscn -- nube_local
extends Node

const NOMBRE := "prueba_sala_ficha"
const _Dif := preload("res://scripts/core/game/ficha_dif.gd")
var j = null
var malos := 0


func _ok(c: bool, t: String) -> void:
	print(("  OK   " if c else "  MAL: ") + t)
	if not c:
		malos += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hueco := Node.new()
	get_tree().root.add_child.call_deferred(hueco)
	await get_tree().process_frame
	get_tree().current_scene = hueco
	Net.ficha.trampas = false   # como en el juego: lo que no es mio, la sala me lo quita
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	_mala_red()
	if not await j.arrancar(NOMBRE, _ranura(), 0):
		_ok(false, "entro en el pueblo")
		await _fin()
		return
	Net.ficha.trampas = true   # (preparar la prueba: dinero para todo)
	Game.money += 500000
	Net.cartera.declarar()
	Net.ficha.trampas = false
	await j._esperar(0.5)
	if not await Net.hogar.necesito_baul():
		_ok(false, "me llega el baul del hogar")
	await _iguales("al entrar")
	await _tienda()
	await _forja()
	await _botica()
	await _personaje()
	await _cebo()
	await _reloj()
	await _trampas()
	await _fin()


# (prueba_sala_ficha_lenta la repite con retraso y perdidas)
# La suya: el puerto sale de ella, y el banco corre varias a la vez.
func _ranura() -> int:
	return 83


func _mala_red() -> void:
	pass


# MI FICHA Y LA DE LA SALA, IGUALES. Se le cuela un cambio que no vale: la sala lo rechaza y me manda la suya entera.
func _iguales(cuando: String) -> void:
	Net.ficha.declarar()
	var mia: Dictionary = _Dif.foto()
	var pack0: bool = Game.pack_inicial_reclamado
	Game.pack_inicial_reclamado = not pack0
	var llego: Array = [false]
	Net.ficha.declarar()
	# (07/12) hasta que la sala me lo DEVUELVE (no la primera ficha que llegue: con el reloj de la sala, llegan solas cada rato)
	llego[0] = await j._hasta(func(): return Game.pack_inicial_reclamado == pack0, 10.0)
	var dif: Dictionary = _Dif.restar(mia, _Dif.foto())
	for uid in (dif.get("j", {}) as Dictionary).keys():   # (lo que corre solo mientras tanto no cuenta)
		for c in ["stamina", "estados_reloj", "current_mp", "current_hp", "mana_heal_left", "mana_heal_turnos", "mana_heal_rate", "estados"]:   # (07/12: los gasta el reloj de la sala)
			(dif["j"][uid] as Dictionary).erase(c)
		if (dif["j"][uid] as Dictionary).is_empty():
			dif["j"].erase(uid)
	if (dif.get("j", {"x": 1}) as Dictionary).is_empty():
		dif.erase("j")
	_ok(llego[0] and dif.is_empty(), "%s, la sala y yo tenemos la misma ficha %s" % [cuando, _claves(dif) if not dif.is_empty() else ""])


func _claves(dif: Dictionary) -> String:
	var out: PackedStringArray = []
	for z in dif:
		if dif[z] is Dictionary:
			for k in dif[z]:
				out.append("%s.%s: %s" % [z, String(k).right(6), str(dif[z][k].keys() if dif[z][k] is Dictionary else dif[z][k]).left(300)])
		else:
			out.append("%s: %s" % [z, str(dif[z])])
	return " · ".join(out)


func _tienda() -> void:
	var base: Resource = load("res://resources/weapons/espada_larga.tres")
	var dinero: int = Game.money
	var armas: int = Game.owned_weapons.size()
	var cobrado: int = await Net.ficha.hacer("tienda.comprar_lote", [[{"base": base, "tier": 1, "n": 1}]])
	_ok(cobrado == Game.tienda.precio_compra_tier(base, 1) and Game.money == dinero - cobrado and Game.owned_weapons.size() == armas + 1,
		"compro una espada: la pago (%d) y esta en mi baul" % cobrado)
	_ok(int(await Net.ficha.hacer("tienda.comprar_lote", [[{"base": load("res://resources/weapons/punos.tres"), "tier": 1, "n": 1}]])) == 0, "lo que no se vende, no")
	_ok(int(await Net.ficha.hacer("tienda.comprar_lote", [[{"base": base, "tier": 1, "n": -3}]])) == 0, "ni cantidades raras")
	var mia: Resource = Game.owned_weapons[-1]
	var pj: PersonajeData = Game.grupo.lider()
	var antes: Resource = pj.equipped_main
	await Net.ficha.hacer("ficha.equipar_arma", [mia, pj])
	_ok(pj.equipped_main == mia and is_same(pj.equip_meta["main"], Game.objetos.item_meta[mia]), "me la equipo (la ranura y la pieza, la misma meta)")
	_ok(int(await Net.ficha.hacer("tienda.vender_equipo", [mia])) == 0, "puesta no se vende")
	await Net.ficha.hacer("ficha.equipar_arma", [antes, pj])
	await _iguales("tras equipar")
	Game.objetos.item_meta[mia]["durabilidad"] = 0.5
	dinero = Game.money
	var cofre: int = Game.cofre_equipo.size()
	_ok(await Net.hogar.meter_en_cofre(mia) and not Game.owned_weapons.has(mia), "la meto en el cofre del hogar")
	await j._hasta(func(): return Net.hogar.cofre_visible().size() > cofre, 5.0)
	var id: int = int(Net.hogar.cofre_visible()[-1]["id"])
	_ok(await Net.hogar.sacar_de_cofre(id) == "" and Game.owned_weapons.size() == armas + 1, "la saco")
	_ok(await Net.hogar.sacar_de_cofre(id) != "", "y no dos veces")
	mia = Game.owned_weapons[-1]
	_ok(is_equal_approx(Game.desgaste.durabilidad_item(mia), 0.5 * Game.desgaste.max_durabilidad_item(mia)) or float(Game.objetos.item_meta[mia]["durabilidad"]) == 0.5, "con su desgaste")
	var cobro: int = await Net.ficha.hacer("tienda.vender_equipo", [mia])
	_ok(cobro > 0 and Game.money == dinero + cobro and Game.tienda.recompra.size() == 1, "la vendo (%d) y queda en Recomprar" % cobro)
	_ok(await Net.ficha.hacer("tienda.recomprar", [0]) and Game.money == dinero and Game.tienda.recompra.is_empty()
		and Game.owned_weapons.size() == armas + 1, "la recompro por lo mismo")
	_ok(not await Net.ficha.hacer("tienda.recomprar", [0]), "y ya no esta en el mostrador")
	await _iguales("tras la tienda")


func _sel(mat: MaterialData, uds: int) -> Dictionary:
	var out: Dictionary = {}
	for cal in [2, 1, 0]:
		var hay: int = Game.baul.cantidad(mat, cal)
		var por: int = MaterialItem.crear(null, cal).unidades_crafteo()
		if hay > 0 and por > 0 and uds > 0:
			var n: int = mini(hay, ceili(float(uds) / por))
			out[cal] = n
			uds -= n * por
	return out


func _forja() -> void:
	var base: Resource = load("res://resources/weapons/espada_corta.tres")
	var metal: MaterialData = null
	var sels: Array = []
	for m in Game.materiales_taller.lingotes_forja():
		sels = []
		for ing in Game.materiales_taller.ingredientes_forja(base, m):
			sels.append(_sel(ing["material"], int(ing["uds"])))
		if not sels.is_empty() and Game.forja.piezas_de_seleccion_forja(base, m, sels) >= 1:
			metal = m
			break
	if metal == null:
		_ok(false, "hay metal para forjar")
		return
	var armas: int = Game.owned_weapons.size()
	var casa: int = Game.baul.total()
	var exp0: float = Game.grupo.lider().herreria_exp
	var items: Array = await Net.ficha.hacer("forja.forjar_tanda", [base, metal, sels, 1])
	await j._hasta(func(): return Game.baul.total() != casa, 5.0)
	_ok(items.size() == 1 and items[0] != null and Game.owned_weapons.has(items[0]) and Game.owned_weapons.size() == armas + 1,
		"forjo una espada con %s: %s" % [metal.nombre, Game.escaparate.item_display_name(items[0]) if items.size() == 1 else "-"])
	_ok(Game.baul.total() < casa and Game.grupo.lider().herreria_exp > exp0, "gasta material (%d -> %d) y entrena el oficio" % [casa, Game.baul.total()])
	# TODO O NADA: pido mas material del que hay
	casa = Game.baul.total()
	var de_mas: Array = sels.map(func(d): return {1: 999999})
	items = await Net.ficha.hacer("forja.forjar_tanda", [base, metal, de_mas, 1])
	_ok(items.is_empty() and Game.baul.total() == casa and Game.owned_weapons.size() == armas + 1, "sin material no hay espada ni se gasta nada (%s)" % Net.ficha.motivo())
	var regalo: Array = sels.map(func(d): return {1: 60, 2: -50})
	items = await Net.ficha.hacer("forja.forjar_tanda", [base, metal, regalo, 1])
	_ok(items.is_empty() and Game.baul.total() == casa, "ni con cantidades negativas (%s)" % Net.ficha.motivo())
	await _iguales("tras forjar")
	var it: Resource = Game.owned_weapons[-1]
	var nucleo: MaterialData = Game.materiales_taller.nucleo_auto(it)
	if nucleo != null and Game.mejora.puede_mejorar(it, nucleo):
		var cat: String = Upgrades.AGUDEZA
		var ok: bool = await Net.ficha.hacer("mejora.mejorar_item", [it, cat, nucleo])
		_ok(ok and Game.mejora.mejoras_actuales(it) == 1, "la mejoro a +1")
	else:
		print("  --   no hay con que mejorarla")
	await j._esperar(1.5)   # que llegue lo que ha gastado la mejora: con mala red viene despues, y se contaba como si fuera de aqui
	casa = Game.baul.total()
	_ok(await Net.ficha.hacer("mejora.fundir_item", [it]) and not Game.owned_weapons.has(it), "la deshago")
	await j._hasta(func(): return Game.baul.total() > casa, 5.0)
	_ok(Game.baul.total() > casa, "y vuelve parte del material")
	await _iguales("tras el taller")


func _botica() -> void:
	for rec in Game.botica.recetas_boticaria():
		var sel: Array = Game.botica.seleccion_auto(rec, 1, false)
		if rec.es_mejora() or Game.mejora.pociones_de_seleccion(rec, sel) < 1:
			continue
		var habia: int = int(Game.consumables.get(rec.resultado, 0))
		var n: int = await Net.ficha.hacer("botica.craftear_con", [rec, sel])
		_ok(n >= 1 and int(Game.consumables.get(rec.resultado, 0)) >= habia, "fabrico %s (%d)" % [rec.nombre(), n])
		return
	print("  --   no hay material para ninguna pocion")


# (06/12, barrida tanda 3) EL CEBO DEL ANZUELO LO PONE LA SALA: el que tengo si, el que no tengo no; y se puede quitar.
func _cebo() -> void:
	var gusano: ConsumableData = load("res://resources/consumables/cebo_gusano.tres")
	var sangui: ConsumableData = load("res://resources/consumables/cebo_sanguijuela.tres")
	Net.ficha.trampas = true   # (preparar: un gusano, ninguna sanguijuela)
	Game.consumables[gusano] = 1
	Game.consumables.erase(sangui)
	Game.cebo_activo = null
	Net.cartera.declarar()
	Net.ficha.trampas = false
	await j._esperar(0.5)
	await Net.ficha.hacer("consumo.poner_cebo", [gusano])
	_ok(Game.cebo_activo == gusano, "pongo el gusano y la sala me lo deja puesto")
	await Net.ficha.hacer("consumo.poner_cebo", [sangui])
	_ok(Game.cebo_activo == gusano, "una sanguijuela que no tengo: la sala no la pone")
	await Net.ficha.hacer("consumo.poner_cebo", [null])
	_ok(Game.cebo_activo == null, "y lo quito")
	await _iguales("tras el cebo")


# (07/12, barrida tanda 2) LA POCION DE MANA GOTEA CON EL RELOJ DE LA SALA (reloj_sala.gd): su juego ya no la gasta. Y como
# juego SOLO, con un menu abierto se para (en multi correria siempre).
func _reloj() -> void:
	var poc: ConsumableData = load("res://resources/consumables/pocion_mana_menor.tres")
	var pj: PersonajeData = Game.grupo.lider()
	Net.ficha.trampas = true
	Game.consumables[poc] = 1
	Net.cartera.declarar()
	pj.current_mp = 1.0
	Net.ficha.declarar()
	Net.ficha.trampas = false
	await j._esperar(0.5)
	_ok(await Net.ficha.hacer("consumo.beber_pocion_fuera", [poc, null]) == true and pj.mana_heal_left > 0.0,
		"me bebo una de mana: la sala la pone a gotear (%.1f)" % pj.mana_heal_left)
	var mp0: float = pj.current_mp
	var q0: float = pj.mana_heal_left
	await j._esperar(2.5)
	_ok(pj.current_mp > mp0 and pj.mana_heal_left < q0, "gotea por el reloj de la sala (%.1f -> %.1f)" % [mp0, pj.current_mp])
	var menu := Node.new()
	add_child(menu)
	Game.menus_juego.abrir_menu(menu)
	await j._hasta(func(): return Net.pausa_solo >= Net.PAUSA_SOLO_TODO, 5.0)
	await j._esperar(1.0)
	var mp1: float = pj.current_mp
	await j._esperar(2.5)
	_ok(Net.pausa_solo >= Net.PAUSA_SOLO_TODO and is_equal_approx(pj.current_mp, mp1),
		"solo y con un menu abierto, no gotea (%.1f -> %.1f)" % [mp1, pj.current_mp])
	Game.menus_juego.cerrar_menu(menu)
	await j._hasta(func(): return Net.pausa_solo < Net.PAUSA_SOLO_TODO, 5.0)
	await j._esperar(2.5)
	_ok(pj.current_mp > mp1 or pj.mana_heal_left <= 0.0, "al cerrarlo sigue (%.1f -> %.1f)" % [mp1, pj.current_mp])
	menu.queue_free()
	await _iguales("tras la pocion")
	# (07/12) UN PLATO: 20 minutos de verdad, y se ven bajar DE SEGUNDO EN SEGUNDO (no a saltos de 5 s).
	var plato: ConsumableData = load("res://resources/consumables/plato_caldo_puerro.tres")
	Net.ficha.trampas = true
	Game.consumables[plato] = 1
	Net.cartera.declarar()
	Net.ficha.trampas = false
	await j._esperar(0.5)
	_ok(await Net.ficha.hacer("consumo.comer_plato", [plato, null]) == true, "me como un caldo (la sala)")
	var seg0: int = _seg_plato(pj)
	_ok(seg0 > 1190 and seg0 <= StatusEffects.PLATO_TURNOS, "dura 20 minutos, en segundos (%d)" % seg0)
	var vistos: Dictionary = {}
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4500:
		vistos[_seg_plato(pj)] = true
		await get_tree().process_frame
	var seg1: int = _seg_plato(pj)
	_ok(seg0 - seg1 >= 3 and seg0 - seg1 <= 6, "en 4,5 s le bajan unos 4 segundos (%d -> %d)" % [seg0, seg1])
	_ok(vistos.size() >= 4, "y se ven de uno en uno, no a saltos de 5 (%s)" % str(vistos.keys()))


# Los segundos que le quedan al plato que lleve encima (-1 sin plato).
func _seg_plato(pj: PersonajeData) -> int:
	for d in pj.estados:
		if bool(StatusEffects.def(int(d.get("id", -1))).get("tiempo_real", false)):
			return int(d.get("turns", 0))
	return -1


func _personaje() -> void:
	var pj: PersonajeData = Game.grupo.lider()
	pj.ability_internal["fuerza"] = float(pj.ability_internal.get("fuerza", 0.0)) + 7.0   # excelia ganada por ahi: es VIVO
	await Net.ficha.hacer("excelia.actualizar_estado", [pj])
	_ok(is_equal_approx(float(pj.ability_consolidado["fuerza"]), float(pj.ability_internal["fuerza"])), "el altar consolida lo ganado")
	var arma: int = Game.saber.clave_loadout(pj)
	var pool: Array = Game.saber.habilidades_equipadas(pj)
	if not pool.is_empty():
		var ab: AbilityData = pool[0]
		await Net.ficha.hacer("saber.desequipar_habilidad", [ab, pj])
		_ok(not Game.saber.habilidades_equipadas(pj).has(ab), "quito una habilidad (arma %d)" % arma)
		_ok(await Net.ficha.hacer("saber.equipar_habilidad", [ab, pj]) and Game.saber.habilidades_equipadas(pj).has(ab), "y la pongo")
	var dinero: int = Game.money
	var pocs: int = Game.consumo.consumibles_total()
	var r: Dictionary = await Net.ficha.hacer("meditacion.meditar", [pj, 1, 10])
	_ok((r.get("tiradas", []) as Array).size() > 0 and r["tiradas"][0]["item"] is ConsumableData and Game.money <= dinero
		and not Game.gacha_historial.is_empty(), "medito: %d tiradas, %d monedas (%s)" % [(r.get("tiradas", []) as Array).size(), dinero - Game.money, r.get("msg", "")])
	_ok(Game.consumo.consumibles_total() >= pocs, "y los libros estan en la bolsa")
	for c in Game.consumables.keys():
		if (c as ConsumableData).es_grimorio() and not Game.saber.hechizos_sabidos(pj).has(c.spell):
			var hay: int = int(Game.consumables[c])
			_ok(await Game.consumo.usar_consumible(c, pj) and Game.saber.hechizos_sabidos(pj).has(c.spell)
				and int(Game.consumables.get(c, 0)) == hay - 1, "estudio %s: lo aprendo y se gasta" % c.nombre)
			break
	var gente: int = Game.plantilla.size()
	dinero = Game.money
	var precio: int = Game.grupo.precio_fichar()
	var nuevo: PersonajeData = await Net.ficha.hacer("grupo.fichar_en_taberna", ["Prueba", {"color": Color.RED}, null])
	_ok(nuevo != null and nuevo.nombre == "Prueba" and Game.plantilla.size() == gente + 1 and Game.money == dinero - precio, "contrato a alguien por %d" % precio)
	await _iguales("tras lo del personaje")


func _trampas() -> void:
	var pj: PersonajeData = Game.grupo.lider()
	var nivel: int = pj.level
	var armas: int = Game.owned_weapons.size()
	pj.level = 50
	pj.base_attack = 9999.0
	Game.objetos.crear_item(load("res://resources/weapons/mandobles.tres"), 9, 7, {})
	Net.ficha.declarar()
	await j._hasta(func(): return pj.level == nivel, 10.0)
	_ok(pj.level == nivel and pj.base_attack < 9999.0 and Game.owned_weapons.size() == armas, "subirme el nivel y darme un mandoble T9: la sala me lo quita")
	_ok(await Net.ficha.hacer("tienda.vender_equipo", [Game.objetos.crear_item(load("res://resources/weapons/mandobles.tres"), 9, 7, {})]) == 0, "ni venderlo antes")
	var dinero: int = Game.money
	var crist: int = Game.cristales.total()
	Game.money += 99999
	Game.cristales.anadir_cristal(9, 0, 50)
	await j._hasta(func(): return Game.money == dinero, 10.0)
	var casa: int = Game.baul.total()
	if await Net.hogar.abrir_taller():
		Game.baul.anadir_de(load("res://resources/materials/pan.tres"), 1, 500)
		Net.hogar.cerrar_taller()
	await j._hasta(func(): return Game.baul.total() == casa, 10.0)
	_ok(Game.baul.total() == casa, "ni meter cosas en el baul de todos (%d)" % Game.baul.total())
	_ok(Game.money == dinero and Game.cristales.total() == crist, "ni darme dinero o cristales: la sala me lo quita (%d)" % Game.money)
	await _iguales("tras las trampas")
	# EL PANEL DE DESARROLLO si puede: es para las pruebas
	Net.ficha.trampas = true
	Game.money += 1234
	pj.level = nivel + 1
	Net.cartera.declarar()
	Net.ficha.declarar()
	Net.ficha.trampas = false
	await j._esperar(1.0)
	await Net.cartera.pedir("comprar_consumible", ["", 0])   # la sala me contesta con su cartera
	_ok(Game.money == dinero + 1234 and pj.level == nivel + 1, "con el panel de desarrollo, dinero y nivel se quedan")
	await _iguales("tras el panel")


func _fin() -> void:
	print("TODO BIEN" if malos == 0 else "%d MAL" % malos)
	await j.cerrar()
	get_tree().quit(0 if malos == 0 else 1)
