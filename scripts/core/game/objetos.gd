# ============================================================
# OBJETOS: añadir armas y armaduras, crear un objeto, el pack inicial y el farolillo perdido
# ============================================================
extends Node


# --- Estado POR OBJETO POSEIDO (baul): el mismo dict que acaba en equip_meta al
# equiparlo, POR REFERENCIA. Asi mejorar el item equipado mejora el item del baul,
# y desequiparlo no pierde sus mejoras. keyed por instancia de Resource. ---
var item_meta: Dictionary = {}

# La meta de una pieza que NO es tuya va pegada al propio objeto con esta clave (ver crear_item).
const META_AJENA := &"_meta_ajena"


# ============================================================
#  BAUL DE EQUIPO (armas/armaduras poseidas) y ALMACEN DEL HOGAR (materiales)
# ============================================================

# Añade un arma/escudo/varita al baul (sin duplicados).
func add_owned_weapon(item: Resource) -> void:
	if item != null and not Game.owned_weapons.has(item):
		Game.owned_weapons.append(item)

# Añade una pieza de armadura al baul (sin duplicados).
func add_owned_armor(pieza: ArmorData) -> void:
	if pieza != null and not Game.owned_armor.has(pieza):
		Game.owned_armor.append(pieza)


# --- FORJA: crear una INSTANCIA propia de un item, con su tier/rareza/mejoras ---
# 'base' es el .tres compartido (plantilla). Se duplica para que cada copia tenga
# su propia identidad: asi puedes tener dos espadas cortas distintas, y llevar una
# en cada mano. Devuelve la instancia creada, ya metida en el baul.
# 'registrar' (por defecto true) mete la pieza en TU baul (owned_*). Se pone a FALSE para el DOBLE
# de otro humano en una pelea de red: ese arma no es tuya, y registrarla te llenaba el inventario de
# copias del compañero (una por cada vez que se unia a tu pelea). Ver ficha_de_dict.
# 'banda' va la ULTIMA y con default a proposito: es el sub-tier del mineral y solo lo usan las
# herramientas, asi que los llamadores de siempre (armas, armaduras, escudos, mochilas) no se tocan.
func crear_item(base: Resource, tier: int, rareza: int, mejoras: Dictionary,
		registrar: bool = true, banda: int = 0) -> Resource:
	if base == null:
		return null
	var copia: Resource = base.duplicate()
	var meta: Dictionary = {
		"tier": maxi(1, tier),
		"rareza": clampi(rareza, 0, Upgrades.RAREZA_SLOTS.size() - 1),
		"mejoras": mejoras.duplicate(),
		"banda": maxi(0, banda),
		# Ruta de la PLANTILLA base. La copia duplicada pierde su resource_path, asi que sin esto
		# no habria forma de reconstruir la pieza en otra maquina (cofre compartido, multi).
		"ruta_base": str(base.resource_path),
	}
	if not registrar:
		# PIEZA AJENA (el doble de un compañero, un muñeco del roster, una vitrina): su meta va PEGADA al
		# objeto y no a item_meta, que es TU baul. Antes entraba en item_meta con el propio objeto de clave:
		# no se liberaba nunca y acababa en tu guardado (50 repintados del roster = 50 piezas fantasma).
		# meta_de y tiene_meta la encuentran igual. Prueba: tools/unitarias/test_item_meta.gd
		copia.set_meta(META_AJENA, meta)
		return copia
	item_meta[copia] = meta
	if copia is ArmorData:
		add_owned_armor(copia as ArmorData)
	elif copia is BackpackData:
		if not Game.owned_mochilas.has(copia):
			Game.owned_mochilas.append(copia as BackpackData)
	elif copia is ToolData:
		# Sin esta rama una herramienta caeria en add_owned_weapon y acabaria en el baul de ARMAS.
		if not Game.owned_tools.has(copia):
			Game.owned_tools.append(copia as ToolData)
	else:
		add_owned_weapon(copia)
	return copia
const PACK_POCION := "res://resources/consumables/pocion_menor.tres"
const PACK_POCIONES_N := 3

# Y EL FAROLILLO, que desde que la mazmorra esta a oscuras es tan red de seguridad como el arma:
# sin el no se ve, y sin carbon el farolillo no alumbra. Va el mas rancio que hay (T1 Comun, sin
# mejoras) y tres carbones vegetales -- unos 15 minutos de luz, que dan para los primeros pisos y
# se acaban. A partir de ahi, o picas carbon o lo haces en la carpinteria.
const PACK_LAMPARA := "res://resources/tools/farolillo_basico.tres"
const PACK_CARBON := "res://resources/materials/carbon_vegetal.tres"
const PACK_CARBON_N := 3

func reclamar_pack_inicial(base_arma: Resource) -> bool:
	if Game.pack_inicial_reclamado or base_arma == null:
		return false
	var arma: Resource = crear_item(base_arma, 1, Upgrades.Rareza.COMUN, {})
	var pocion: Resource = load(PACK_POCION)
	if pocion != null:
		Game.consumo.add_consumable(pocion as ConsumableData, PACK_POCIONES_N)
	# El farolillo pasa por crear_item como cualquier pieza forjada: asi tiene su entrada en
	# item_meta (T1, Comun, banda 0) y radio_lampara puede leerla. Sin meta seria "no forjada" y
	# no alumbraria mas que el suelo duro.
	var base_lampara: Resource = load(PACK_LAMPARA)
	if base_lampara != null:
		var farol: Resource = crear_item(base_lampara, 1, Upgrades.Rareza.COMUN, {})
		Game.utiles.equipar_herramienta(farol as ToolData)
	var brasa: Resource = load(PACK_CARBON)
	if brasa != null:
		for i in PACK_CARBON_N:
			Game.bolsa_pesca.guardar_material(MaterialItem.crear(brasa as MaterialData,
				MaterialItem.Calidad.NORMAL))
	Game.pack_inicial_reclamado = true
	print("[tienda] Reclamas el pack inicial: %s + %d pociones + farolillo y %d carbones." % [
		Game.escaparate.item_display_name(arma), PACK_POCIONES_N, PACK_CARBON_N])
	return true


# REPARACION de los invitados de un mundo compartido que perdieron el farolillo: hasta el 14/09/2026
# la lampara no viajaba en el JugadorData (ver Net.partida.jd_a_dict) y cada autoguardado se la borraba. Como
# ya habian reclamado el pack, no habia forma de recuperarla. Solo se devuelve la del pack, y solo a
# quien lo reclamo y no tiene NINGUNA lampara: a nadie se le regala una segunda.
func _devolver_farolillo_perdido() -> void:
	if not Game.pack_inicial_reclamado or Game.equipped_lampara != null:
		return
	for t in Game.owned_tools:
		if t is ToolData and int((t as ToolData).tipo) == ToolData.Tipo.LAMPARA:
			return
	var base_lampara: Resource = load(PACK_LAMPARA)
	if base_lampara == null:
		return
	var farol: Resource = crear_item(base_lampara, 1, Upgrades.Rareza.COMUN, {})
	Game.utiles.equipar_herramienta(farol as ToolData)
	print("[mundo] se devuelve el farolillo del pack a un jugador que lo habia perdido")
