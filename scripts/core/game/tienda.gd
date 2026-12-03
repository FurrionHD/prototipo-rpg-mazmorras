# ============================================================
# LA TIENDA: comprar, vender y recompra
# ============================================================
extends Node


# ============================================================
#  TIENDA: dinero, venta (bolsa/hogar/equipo), recompra, compra y PACK INICIAL
#  Toda la math vive aqui; shop_menu.gd solo pinta.
# ============================================================

func puede_pagar(precio: int) -> bool:
	return Game.money >= precio

func ingresar(n: int) -> void:
	Game.money += maxi(0, n)

# Cobra `precio` (false y no cobra nada si no llegas).
func gastar(precio: int) -> bool:
	if precio < 0 or not puede_pagar(precio):
		return false
	Game.money -= precio
	return true

# Precio de COMPRA de una plantilla (arma/escudo/varita/armadura/poción/grimorio) a T1/Comun.
func precio_compra(base: Resource) -> int:
	if base == null:
		return 0
	return maxi(0, int(base.get("valor_base")))

# Recargo del mostrador T2 (el que se abre al matar al Rey Slime): todo cuesta esto por su precio
# T1. Sale de la capacidad adquisitiva de los pisos 7-12 (cristales de categoria 8-9 = 256-324
# frente a los 100-144 de la zona T1) y encaja con la escala que ya usan las pociones (la "media"
# vale 3.8x la "menor").
#
# OJO: es una constante APARTE de TIER_GROWTH (2.2) A PROPOSITO, aunque las dos hablen de "T2".
# TIER_GROWTH es cuanto SUBE LA POTENCIA por tier; esto es cuanto COBRA EL TENDERO. Estan
# desacopladas para que el equipo T2 de tienda cueste (x3.3) mas de lo que rinde (x2.2): la tienda
# es la via comoda y cara, la forja sigue siendo la barata. No las unifiques.
const T2_PRECIO_MULT := 3.3

# El mostrador T2 lo abre el REY SLIME (piso 6): hasta que no cae, ni se enseña. El hito ya vive en
# `bosses_derrotados`, que se guarda y se carga con la partida, asi que esto NO necesita ningun flag
# nuevo en SaveData: preguntarlo aqui es suficiente y no se puede desincronizar.
const PISO_TIENDA_T2 := 6

func tienda_t2_abierta() -> bool:
	# MULTIJUGADOR: el surtido de partida lo manda el mundo del HOST (flag del handshake), PERO
	# desde el hito 5.3 el jefe puede caer EN SESION y entonces se abre para todos (decision del
	# usuario: el atajo y la tienda son de todos; lo que NO se comparte es el credito de nivel, que
	# va por personaje en guardianes_vencidos). Net.jefes._boss_caido apunta el hito en cada maquina, asi
	# que basta con mirar tambien el progreso propio.
	if Net.activo and not Net.es_host:
		return Net.tienda_t2_host or Game.reloj_jefes.boss_derrotado(PISO_TIENDA_T2)
	return Game.reloj_jefes.boss_derrotado(PISO_TIENDA_T2)

# Precio de compra de una plantilla al TIER en el que la vende ese mostrador.
func precio_compra_tier(base: Resource, tier: int) -> int:
	var p: int = precio_compra(base)
	if tier <= 1:
		return p
	return maxi(0, int(round(float(p) * T2_PRECIO_MULT)))

# Lo que el tendero PAGA por tu equipo usado: una fraccion del precio de tienda. Ese mismo
# importe es el que costara RECOMPRARLO (no hay margen: el tendero te lo guarda, no te lo
# revende con recargo).
const REVENTA_EQUIPO := 0.4

func precio_venta_equipo(item: Resource) -> int:
	if item == null:
		return 0
	# El tier y las mejoras suben el valor: no es lo mismo una daga recien comprada que una
	# daga T3 +4. La rareza no toca aqui (solo abre huecos de mejora, ya contados en `n`).
	var m: Dictionary = Game.desgaste.meta_de(item)
	var mult: float = Game.desgaste.tier_mult(int(m["tier"])) * (1.0 + 0.25 * float(Upgrades.total_mejoras(m["mejoras"])))
	return maxi(1, int(round(precio_compra(item) * mult * REVENTA_EQUIPO)))

# Precio de venta de un item de bolsa/hogar (cristal o material). Es su valor_estimado tal
# cual: lo que el inventario ya te enseña es lo que te pagan, sin sorpresas.
func precio_venta_item(item: Resource) -> int:
	if item == null:
		return 0
	return maxi(0, int(item.call("valor_estimado")))


# --- VENDER cristales/materiales ---
# Vende `cantidad` unidades equivalentes a `modelo`, sacandolas de la BOLSA o del baul del
# HOGAR (desde_hogar). Devuelve lo cobrado.
func vender_item(modelo: Resource, cantidad: int, desde_hogar: bool = false) -> int:
	if modelo == null or cantidad <= 0:
		return 0
	# MULTIJUGADOR: vender del baul compartido exige tener el candado del taller (si no, se
	# operaria sobre un mirror desfasado). Vender de la BOLSA (personal) va siempre.
	if desde_hogar and not Net.hogar.tengo_taller():
		return 0
	var total: int = 0
	var vendidos: int = 0
	while vendidos < cantidad:
		var item: Resource = _sacar_del_hogar(modelo) if desde_hogar else Game.al_suelo._sacar_de_bolsa(modelo)
		if item == null:
			break
		total += precio_venta_item(item)
		vendidos += 1
	if vendidos > 0:
		ingresar(total)
		print("[tienda] Vendes %d x %s por %d. Dinero: %d" % [
			vendidos, Game.al_suelo._nombre_item(modelo), total, Game.money])
	return total

# Saca del baul del hogar UNA unidad equivalente al modelo (gemelo de _sacar_de_bolsa).
func _sacar_del_hogar(modelo: Resource) -> Resource:
	if not (modelo is MaterialItem):
		return null
	return Game.baul.sacar_uno(modelo)

# Dos unidades de material son la MISMA a efectos de vender/soltar: misma especie, calidad y TALLA. La
# talla faltaba: los menus agrupan los peces por talla (valen distinto, ver MaterialItem.valor_estimado)
# pero aqui se sacaba cualquiera de la especie, asi que vendiendo el monton de 12 cm podia irse el trofeo
# de 30 y cobrar otra cosa de lo anunciado. roundi, igual que la clave de los montones.
func _mismo_material(a: MaterialItem, b: MaterialItem) -> bool:
	return Monton.clave_de(a) == Monton.clave_de(b)

# Lo que te pagan por una poción/grimorio: la misma fraccion que por el equipo. No van al
# mostrador de recompra (son apilables y el tendero los vende de serie: si te arrepientes,
# vuelves a comprarlos en la pestaña Tienda).
func precio_venta_consumible(c: ConsumableData) -> int:
	if c == null:
		return 0
	return maxi(1, int(round(precio_compra(c) * REVENTA_EQUIPO)))

# Vende n unidades de una poción/grimorio del inventario. Devuelve lo cobrado.
func vender_consumible(c: ConsumableData, n: int) -> int:
	if c == null or n <= 0:
		return 0
	var vendidos: int = 0
	while vendidos < n and Game.consumo.gastar_consumible(c):
		vendidos += 1
	if vendidos <= 0:
		return 0
	var total: int = precio_venta_consumible(c) * vendidos
	ingresar(total)
	print("[tienda] Vendes %d x %s por %d. Dinero: %d" % [vendidos, c.nombre, total, Game.money])
	return total


# Vacia la bolsa de cristales de un clic (lo que hacia la tienda vieja).
func vender_todos_cristales() -> int:
	if Game.cristales.esta_vacio():
		return 0
	var total: int = 0
	for c in Game.cristales.montones():
		for k in int(c.n):
			total += precio_venta_item(c)   # una a una: cada cristal tira su precio
	var n: int = Game.cristales.total()
	Game.cristales.vaciar()
	ingresar(total)
	print("[tienda] Vendes %d cristales por %d. Dinero: %d" % [n, total, Game.money])
	return total


# --- VENDER equipo, con derecho a RECOMPRA ---
# Historial de lo que le has vendido al tendero: {item, precio}, el mas reciente al final.
# Es de SESION (no se guarda): el tendero no te guarda el trasto entre partidas. Al pasarse
# de RECOMPRA_MAX, lo mas viejo se pierde de verdad.
const RECOMPRA_MAX := 7
var recompra: Array = []

func vender_equipo(item: Resource) -> int:
	if item == null:
		return 0
	# item_equipado es EL predicado bueno: mira a la plantilla ENTERA (no solo al lider) y conoce la
	# mochila. Aqui habia una comprobacion propia -- equipped_main/off + los slots de armadura del
	# lider -- que no sabia de mochilas, asi que se podia vender la que llevabas puesta, y tampoco
	# veia lo que llevaba encima un compañero. Es el mismo predicado que usa puede_fundir.
	if Game.mejora.item_equipado(item):
		print("[tienda] No vendes lo que lleva puesto alguien del grupo: quitaselo antes.")
		return 0
	var precio: int = precio_venta_equipo(item)
	# Cada array esta TIPADO, asi que erase() con el objeto equivocado revienta: cada clase al suyo.
	# La mochila vive en owned_mochilas, y por no tener rama aqui no se podia vender.
	if item is ArmorData:
		Game.owned_armor.erase(item)
	elif item is BackpackData:
		Game.owned_mochilas.erase(item)
	elif item is ToolData:
		Game.owned_tools.erase(item)
	else:
		Game.owned_weapons.erase(item)
	recompra.append({"item": item, "precio": precio})
	while recompra.size() > RECOMPRA_MAX:
		recompra.pop_front()
	ingresar(precio)
	print("[tienda] Vendes %s por %d. Dinero: %d" % [Game.escaparate.item_display_name(item), precio, Game.money])
	return precio

# Recompra la entrada `idx` del historial por lo mismo que te pagaron. El objeto vuelve TAL
# CUAL (misma instancia, misma item_meta): sigue siendo tu espada +3, no una copia nueva.
func recomprar(idx: int) -> bool:
	if idx < 0 or idx >= recompra.size():
		return false
	var e: Dictionary = recompra[idx]
	if not gastar(int(e["precio"])):
		return false
	var item: Resource = e["item"]
	if item is ArmorData:
		Game.add_owned_armor(item as ArmorData)
	elif item is BackpackData:
		if not Game.owned_mochilas.has(item):
			Game.owned_mochilas.append(item)
	elif item is ToolData:
		if not Game.owned_tools.has(item):
			Game.owned_tools.append(item as ToolData)
	else:
		Game.add_owned_weapon(item)
	recompra.remove_at(idx)
	print("[tienda] Recompras %s por %d. Dinero: %d" % [
		Game.escaparate.item_display_name(item), int(e["precio"]), Game.money])
	return true


# --- COMPRAR ---
# Compra una pieza de equipo en el mostrador de un TIER concreto (el de siempre vende a T1; el que
# abre el Rey Slime, a T2). Sale con identidad propia, sin mejoras y siempre COMUN: la rareza no se
# compra, sale de la forja.
func comprar_equipo_tier(base: Resource, tier: int) -> Resource:
	var precio: int = precio_compra_tier(base, tier)
	if not gastar(precio):
		return null
	var item: Resource = Game.crear_item(base, tier, Upgrades.Rareza.COMUN, {})
	print("[tienda] Compras %s por %d. Dinero: %d" % [Game.escaparate.item_display_name(item), precio, Game.money])
	return item

func comprar_consumible(base: ConsumableData, n: int = 1) -> bool:
	if base == null or n <= 0:
		return false
	var precio: int = precio_compra(base) * n
	if not gastar(precio):
		return false
	Game.consumo.add_consumable(base, n)
	print("[tienda] Compras %d x %s por %d. Dinero: %d" % [n, base.nombre, precio, Game.money])
	return true


# --- COMPRAR COMIDA (la despensa del tendero) ---
# Lo que se compra en la seccion de Comida NO es un consumible: es un MATERIAL de bolsa, igual que
# la carne o el pescado, porque su destino es una RECETA. Por eso hace falta esta funcion y no vale
# comprar_consumible: hay que fabricar unidades de verdad (MaterialItem), no sumar a un contador.
#
# El MARGEN es lo que impide el lavado: al revenderlo el tendero paga valor_estimado, que a calidad
# normal es el valor_base pelado. Sin margen, comprar y vender saldria gratis y la tienda seria un
# armario infinito. Con el, cada viaje de ida y vuelta te cuesta la mitad.
const COMIDA_MARGEN := 2.0

func precio_comida(base: MaterialData) -> int:
	if base == null:
		return 0
	return maxi(1, int(round(float(base.valor_base) * COMIDA_MARGEN)))


func comprar_material(base: MaterialData, n: int = 1) -> bool:
	if base == null or n <= 0:
		return false
	var precio: int = precio_comida(base) * n
	if not gastar(precio):
		return false
	# NO se mira la sobrecarga a proposito: recolectar tampoco la mira. Pasarte de peso te FRENA
	# (esta_sobrecargado), no te impide coger cosas.
	Game.guardar_material(MaterialItem.crear(base, MaterialItem.Calidad.NORMAL))   # una, por el embudo (carbon aparte)
	if n > 1:
		(Game.carbonera if int(base.tipo) == MaterialData.Tipo.COMBUSTIBLE else Game.bolsa).anadir_de(
			base, MaterialItem.Calidad.NORMAL, n - 1)
	Game.materiales_taller.descubrir(base)
	print("[tienda] Compras %d x %s por %d. Dinero: %d" % [n, base.nombre, precio, Game.money])
	return true


# Precio de UNA unidad de lo que hay en un mostrador de un TIER. Al EQUIPO le pone el recargo del tier
# (el tier no vive en el .tres); a las pociones NO, porque las T2 ya son recursos aparte con su propio
# valor_base y multiplicarlas otra vez las cobraria dos veces. La comida lleva su margen y no escala.
func precio_mostrador(base: Resource, tier: int) -> int:
	if base is ConsumableData:
		return precio_compra(base)
	if base is MaterialData:
		return precio_comida(base as MaterialData)
	return precio_compra_tier(base, tier)


# LA CESTA DE LA COMPRA: [{base, tier, n}]. O se compra ENTERA o nada: si al tendero le pagas la mitad
# de la cesta y te quedas sin dinero a medias, no sabes que te has llevado. Devuelve lo cobrado (0 = no
# llegaba o no habia nada).
func comprar_lote(entradas: Array) -> int:
	var total: int = 0
	for e in entradas:
		total += precio_mostrador(e["base"], int(e["tier"])) * maxi(0, int(e["n"]))
	if total <= 0 or not puede_pagar(total):
		return 0
	var antes: int = Game.money
	for e in entradas:
		var base: Resource = e["base"]
		var n: int = maxi(0, int(e["n"]))
		if base is ConsumableData:
			comprar_consumible(base as ConsumableData, n)
		elif base is MaterialData:
			comprar_material(base as MaterialData, n)
		else:
			for _i in range(n):
				comprar_equipo_tier(base, int(e["tier"]))
	return antes - Game.money
