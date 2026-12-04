# ============================================================
#  catalogo_tienda.gd  (sin class_name: lo usan los menus de compra y cartera_ops.gd por preload)
#  LO QUE SE VENDE EN EL PUEBLO, EN UN SOLO SITIO (SALA DUENA, tanda 1, 04/12).
#
#  Antes vivia en los MENUS (tienda_comprar.CAT_POCIONES, fishing_book_menu.CAT_CEBOS...) y la tienda se fiaba de lo
#  que le pasara el menu. Con la sala duena, la SALA comprueba que lo que pides esta a la venta, y tiene que mirar la
#  MISMA lista que enseña el menu: por eso esta aqui y los menus la leen de aqui.
#  El T2 lo abre el Rey Slime (Game.tienda.tienda_t2_abierta); la comida, el puesto que este abierto a esa hora
#  (VendedoresPlan).
# ============================================================
extends RefCounted

# Solo las pociones BASE: las +1/+2 te las mejora la boticaria.
const POCIONES: Array[String] = [
	"res://resources/consumables/pocion_menor.tres",
	"res://resources/consumables/pocion_mana_menor.tres",
	"res://resources/consumables/piedra_retorno.tres",
]
const POCIONES_T2: Array[String] = [
	"res://resources/consumables/pocion_media.tres",
	"res://resources/consumables/pocion_mana_media.tres",
	"res://resources/consumables/piedra_retorno_t2.tres",
]
# Los cebos los vende el libro de pesca.
const CEBOS: Array[String] = [
	"res://resources/consumables/cebo_gusano.tres",
]
const CEBOS_T2: Array[String] = [
	"res://resources/consumables/cebo_sanguijuela.tres",
]

# Topes por compra (los mismos que los menus): ni negativos ni cantidades absurdas.
const TOPE_PUNADO := 99


# ¿Esta a la venta esta pocion o cebo AHORA? (el T2 solo si el Rey Slime ha caido)
static func consumible_en_venta(base: Resource) -> bool:
	if not (base is ConsumableData):
		return false
	var ruta: String = base.resource_path
	if POCIONES.has(ruta) or CEBOS.has(ruta):
		return true
	return (POCIONES_T2.has(ruta) or CEBOS_T2.has(ruta)) and Game.tienda.tienda_t2_abierta()


# LA TIENDA, por tier: la mochila basica es la unica que se compra hecha (las buenas las cose el peletero) y las armaduras, los
# 5 tipos x los 5 huecos.
const MOCHILAS: Array[String] = ["res://resources/backpacks/mochila_basica.tres"]
const ARMADURAS: Array[String] = ["cuero", "hierro", "hierro_completo", "placas", "tela"]


static func en_venta(base: Variant, tier: int) -> bool:
	if base is ConsumableData:
		return tier == 1 and consumible_en_venta(base)
	if not (base is Resource) or tier < 1 or tier > 2 or (tier == 2 and not Game.tienda.tienda_t2_abierta()):
		return false
	var ruta: String = (base as Resource).resource_path
	if base is ArmorData:
		for t in ARMADURAS:
			for h in Game.escaparate.ARMOR_SLOT_ORDEN:
				if ruta == "res://resources/armor/%s_%s.tres" % [t, h]:
					return true
		return false
	return CatalogoEquipo.ARMAS.has(ruta) or CatalogoEquipo.SECUNDARIAS.has(ruta) or MOCHILAS.has(ruta)


# ¿Vende ESE puesto del mercadillo esta comida, y esta abierto AHORA?
static func comida_en_venta(base: Resource, vendedor: int) -> bool:
	if not (base is MaterialData) or vendedor < 0 or vendedor >= VendedoresPlan.VENDEDORES.size():
		return false
	if not VendedoresPlan.vende(vendedor, CicloDia.segundo()):
		return false
	for m in VendedoresPlan.genero(vendedor):
		if m == base:
			return true
	return false
