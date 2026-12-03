# ============================================================
# PASAR PIEZAS Y FICHAS POR LA RED, y como se llaman y se ven
# ============================================================
extends Node


# --- COFRE COMPARTIDO (multi): serializar una pieza para mandarla por red y reconstruirla ---
# No basta la ruta: la identidad de gameplay (tier/rareza/mejoras/durabilidad/capacidad) vive en
# item_meta por instancia. Se empaqueta todo. {} solo si NI SIQUIERA se puede averiguar de que
# plantilla salio la pieza (ver ruta_base_de, que ademas repara las viejas).
func serializar_equipo(item: Resource) -> Dictionary:
	if item == null:
		return {}
	var m: Dictionary = Game.desgaste.meta_de(item)
	var ruta: String = Game.plantillas_item.ruta_base_de(item)
	if ruta == "":
		return {}
	var clase: String = "armadura" if item is ArmorData else \
		("mochila" if item is BackpackData else ("herramienta" if item is ToolData else "arma"))
	var cap: int = int(item.get("capacidad")) if item is BackpackData else 0
	return {
		"ruta": ruta,
		"tier": int(m.get("tier", 1)),
		"rareza": int(m.get("rareza", 0)),
		"mejoras": (m.get("mejoras", {}) as Dictionary).duplicate(),
		"durabilidad": float(m.get("durabilidad", 1.0)),
		# Sub-tier del metal: hoy solo lo llevan las herramientas, el resto manda 0 y nadie lo lee.
		"banda": int(m.get("banda", 0)),
		# LAS RUNAS (08/10): set y sub-stats. Sin esto el doble de un compañero peleaba sin ellas.
		"runas": (m.get("runas", {}) as Dictionary).duplicate(true),
		"capacidad": cap,
		"clase": clase,
		"desc": item_display_name(item),
	}


# Reconstruye una pieza serializada, con su meta. null si la ruta ya no vale. 'registrar' (por
# defecto true) la mete en TU baul (cofre compartido); FALSE para el doble de otro humano en una
# pelea de red, que no es tuyo (ver crear_item y ficha_de_dict).
func deserializar_equipo(d: Dictionary, registrar: bool = true) -> Resource:
	# Ranura VACIA: serializar_equipo devuelve {} para lo que no existe (y para lo que no tiene
	# ruta_base), asi que aqui llegan diccionarios sin ruta de forma normal — no es un error. Sin
	# este corte, load("") escupe un "Resource file not found: res://" por cada ranura vacia de cada
	# ficha que viaja por la red, y en una pelea compartida eso son decenas de lineas rojas.
	var ruta: String = str(d.get("ruta", ""))
	if ruta == "":
		return null
	var base: Resource = load(ruta)
	if base == null:
		# Esto NO es normal: alguien mando una ruta que aqui no existe. Callarlo fue justo lo que
		# tapo que viajara la ruta del guardado del otro (ver _ruta_plantilla_valida).
		push_warning("[equipo] no se pudo reconstruir '%s': la ruta '%s' no carga" % [
			str(d.get("desc", "?")), ruta])
		return null
	var item: Resource = Game.crear_item(base, int(d.get("tier", 1)), int(d.get("rareza", 0)),
		d.get("mejoras", {}), registrar, int(d.get("banda", 0)))
	if item == null:
		return null
	Game.desgaste.meta_de(item)["durabilidad"] = float(d.get("durabilidad", 1.0))
	if not (d.get("runas", {}) as Dictionary).is_empty():
		Game.desgaste.meta_de(item)["runas"] = (d["runas"] as Dictionary).duplicate(true)
	if item is BackpackData and int(d.get("capacidad", 0)) > 0:
		item.set("capacidad", int(d["capacidad"]))
	return item


# ============================================================
#  LA FICHA DE ESCAPARATE: como se manda a UNA PERSONA para DIBUJARLA
# ============================================================
# Aspecto (cara, color, ropa, pelo) + LO QUE LLEVA PUESTO, y nada mas. Es el tercer serializador de
# personaje del proyecto y tiene su motivo:
#   - ficha_a_dict (net.gd) manda el DOBLE que va a PELEAR: stats, hechizos, cooldowns, colas de
#     pocion... muchisimo mas de lo que hace falta para pintar un muñeco.
#   - jd_a_dict manda a una PERSONA a VIVIR en otro mundo: mas todavia.
#   - esto manda lo que se VE, y va a dos sitios donde antes no viajaba NADA de equipo: el roster de
#     un combate espejado (el aliado salia de cuadrado de color) y el saludo de red (el otro jugador
#     se veia siempre sin armadura, sin arma y sin escudo por el mapa).
#
# El equipo va por serializar_equipo, o sea IDENTIDAD (ruta de la plantilla + tier/rareza/mejoras) y
# no la copia del objeto: eso es lo que evita el problema de las listas congeladas, y ademas es lo
# que JugadorSprites necesita para elegir la paleta (familia, tier y numero de mejoras).
# Y de la FOTO, su huella ("imagen_huella", ver Net.fotos): el roster de una pelea viaja con cada alta.
const RANURAS_A_LA_VISTA := ["equipped_main", "equipped_off", "equipped_casco", "equipped_pecho",
	"equipped_manos", "equipped_pantalones", "equipped_botas"]


func pj_a_dict(pj: PersonajeData) -> Dictionary:
	if pj == null:
		return {}
	var d: Dictionary = pj.aspecto_completo()
	d.erase("imagen")
	d["imagen_huella"] = Net.fotos.huella_de_pj(pj)
	var eq: Dictionary = {}
	for r in RANURAS_A_LA_VISTA:
		var pieza: Resource = pj.get(r)
		if pieza == null:
			continue   # ranura vacia: no se manda un {} por cada hueco
		eq[r] = serializar_equipo(pieza)
	d["equipo"] = eq
	d["nombre"] = pj.nombre
	return d


# Lo contrario: una ficha SOLO PARA PINTAR. No es la persona -- no tiene stats, ni inventario, ni
# uid, ni dueño -- y no debe usarse para nada que no sea dibujarla.
#
# 'registrar = false' en el equipo NO es opcional: esto reconstruye piezas de OTRA persona en cada
# roster y en cada saludo, y registrarlas las metia en tu baul. Es el mismo cuidado que ficha_de_dict.
func pj_de_dict(d: Dictionary) -> PersonajeData:
	var pj := PersonajeData.new()
	if d.is_empty():
		return pj
	pj.nombre = String(d.get("nombre", ""))
	pj.aplicar_aspecto(d)
	Net.fotos.poner_en(pj, int(d.get("imagen_huella", 0)))   # ya, o en cuanto llegue
	var eq: Dictionary = d.get("equipo", {})
	for r in RANURAS_A_LA_VISTA:
		if not eq.has(r):
			continue
		var item: Resource = deserializar_equipo(eq[r], false)
		if item == null:
			continue
		pj.set(r, item)
		# Y su meta EQUIPADA apuntando al MISMO dict que la del objeto: el tier y las mejoras -- que
		# es de donde salen la paleta y el brillo de la pieza -- se leen por equip_meta[slot], no del
		# objeto. Misma invariante que ficha_de_dict y _realinear_equip_meta.
		pj.equip_meta[r.replace("equipped_", "")] = Game.desgaste.meta_de(item)
	return pj


# Saca una pieza de MI baul (owned_*) y olvida su meta. La usa el cofre al depositar. false si la
# lleva alguien puesta (no se deposita equipo en uso).
func sacar_de_baul(item: Resource) -> bool:
	# item_equipado y NO quien_lleva: la MOCHILA es del GRUPO (mochila_equipo), no de un equipped_*,
	# asi que quien_lleva devuelve null para ella y la mochila que llevabas puesta se podia meter en
	# el cofre del hogar (via Net.hogar.meter_en_cofre, que pasa por aqui) sin quitartela.
	if item == null or Game.mejora.item_equipado(item):
		return false
	# OJO: Array.erase() devuelve void en GDScript; se comprueba la pertenencia ANTES.
	var fuera := false
	if item is ArmorData:
		fuera = Game.owned_armor.has(item)
		Game.owned_armor.erase(item)
	elif item is BackpackData:
		fuera = Game.owned_mochilas.has(item)
		Game.owned_mochilas.erase(item)
	elif item is ToolData:
		fuera = Game.owned_tools.has(item)
		Game.owned_tools.erase(item)
	else:
		fuera = Game.owned_weapons.has(item)
		Game.owned_weapons.erase(item)
	if fuera:
		Game.item_meta.erase(item)
	return fuera


# Nombre para mostrar: "Espada corta +3  ·  T2 Epico". Como ahora puedes tener
# varias copias de la misma plantilla, el nombre a secas ya no las distingue.
func item_plus(item: Resource) -> String:
	if item == null:
		return ""
	var n: int = Upgrades.total_mejoras(Game.desgaste.meta_de(item)["mejoras"])
	return "" if n == 0 else " +%d" % n

func item_display_name(item: Resource) -> String:
	if item == null:
		return "(nada)"
	# Lo de bolsa (cristal, material, consumible) no tiene mejoras, tier de pieza ni rareza: su nombre
	# de siempre. Antes un cristal en el suelo decia "Recoger Resource(MaterialItem)::nombre · T1 Comun".
	if item is Cristal or item is MaterialItem or item is ConsumableData:
		return Game.al_suelo._nombre_item(item)
	var m: Dictionary = Game.desgaste.meta_de(item)
	var n: int = Upgrades.total_mejoras(m["mejoras"])
	var txt: String = str(item.get("nombre"))
	if n > 0:
		txt += " +%d" % n
	return "%s  ·  T%d %s" % [txt, int(m["tier"]), Upgrades.rareza_nombre(int(m["rareza"]))]

# El COLOR de la rareza de una pieza, y lo alto que esta en la escala (para el brillo de los
# destellos). Van aqui porque quien sabe la rareza de un item es meta_de, y los piden los SEIS menus
# donde aparece una pieza: sin esto, cada uno repetiria int(Game.meta_de(item)["rareza"]) a mano.
func color_rareza_de(item: Resource) -> Color:
	return Upgrades.rareza_color(int(Game.desgaste.meta_de(item)["rareza"]))

func intensidad_rareza_de(item: Resource) -> float:
	return Upgrades.rareza_intensidad(int(Game.desgaste.meta_de(item)["rareza"]))

# Piezas del baul que encajan en un slot concreto ("casco", "pecho", ...).
func owned_armor_de_slot(slot: String) -> Array:
	var idx: int = ARMOR_SLOT_ORDEN.find(slot)
	var res: Array = []
	for p in Game.owned_armor:
		if int(p.slot) == idx:
			res.append(p)
	return res

# Orden de ArmorData.Slot (CASCO, PECHO, MANOS, PANTALONES, BOTAS).
const ARMOR_SLOT_ORDEN := ["casco", "pecho", "manos", "pantalones", "botas"]


# HOGAR: guarda en el baul los MATERIALES de la bolsa. Los CRISTALES no: esos hay que
# venderlos en la tienda si o si. Devuelve cuantos materiales guardo.
func guardar_materiales_en_hogar() -> int:
	# MULTIJUGADOR: mover al baul compartido exige tener el candado del taller (la UI lo coge
	# antes). Sin el, se bloquea para no desincronizar el baul del host.
	if not Net.hogar.tengo_taller():
		return 0
	var n: int = Game.bolsa.total()
	if n == 0:
		return 0
	for m in Game.bolsa.montones():
		Game.baul.anadir(m)   # con su n
	Game.bolsa.vaciar()
	print("[hogar] Guardas %d materiales. Total en casa: %d" % [n, Game.baul.total()])
	return n


# HOGAR, EL CAMINO DE VUELTA: saca materiales del baul y los mete en la bolsa. Hasta ahora esto no
# existia — del almacen solo se salia VENDIENDO (_sacar_del_hogar) o crafteando —, y hace falta para
# poder llevarte tus materiales a un mundo compartido: al entrar en el mundo de otro solo viaja la
# BOLSA, asi que lo que tengas guardado en casa hay que recogerlo antes.
#
# 'todo' = true se lo lleva ENTERO aunque te sobrecargue, que es justo lo que se quiere para mudarse:
# la sobrecarga en este juego no es un muro, solo enciende el aviso y te frena gradualmente (ver
# esta_sobrecargado y el multiplicador de velocidad). Cortar por capacidad haria imposible vaciar un
# baul grande. Con 'todo' = false se coge solo lo que no te ralentice, que es lo normal del dia a dia.
#
# OJO con el tope del modo prudente: NO es la capacidad, es overload_threshold (hoy el 90%). Empiezas
# a ir lento AHI, no al llenarla del todo, asi que llenar hasta el 100% dejaba al jugador
# arrastrandose con el boton que precisamente sirve para no ir lento. Se lee de la variable, asi que
# mover el umbral mueve tambien este tope solo: no hay ningun 0.8 escrito a mano por ahi.
#
# Devuelve cuantos se recogieron.
func recoger_materiales_del_hogar(todo: bool = true) -> int:
	# El mismo candado que para depositar: en multi el baul es del host y no se toca sin el taller.
	if not Net.hogar.tengo_taller():
		return 0
	if Game.baul.esta_vacio():
		return 0
	var cogidos: int = 0
	if todo:
		for m in Game.baul.montones():
			Game.bolsa.anadir(m)   # con su n
		cogidos = Game.baul.total()
		Game.baul.vaciar()
	else:
		# Solo hasta el umbral de sobrecarga, monton a monton: de cada uno, los que quepan.
		var libre: float = (Game.ficha.capacidad_carga() * Game.overload_threshold) - Game.ficha.peso_actual()
		for e in Game.baul.montones().duplicate():
			var w: float = e.peso()
			var caben: int = int(e.n) if w <= 0.0 else mini(int(e.n), int(floor(libre / w)))
			if caben <= 0:
				continue   # este no cabe, pero puede que uno mas ligero de mas adelante si
			Game.bolsa.anadir(e, caben)
			Game.baul.quitar(e, caben)
			libre -= w * caben
			cogidos += caben
	print("[hogar] Recoges %d materiales%s. Quedan en casa: %d. Carga: %.1f/%.1f%s" % [
		cogidos, " (todo)" if todo else " (hasta el umbral de sobrecarga)",
		Game.baul.total(), Game.ficha.peso_actual(), Game.ficha.capacidad_carga(),
		"  SOBRECARGADO" if Game.ficha.esta_sobrecargado() else ""])
	return cogidos


# HOGAR, DE MONTON EN MONTON: mueve los materiales IGUALES a 'modelo' (mismo material, calidad y talla,
# que es lo que apila la rejilla) de la bolsa a casa (a_casa = true) o al reves. 'cuantos' < 0 = todo
# el monton. Como llevarse el monton lo decides tu mirando la rejilla, al sacar NO se corta por peso
# (igual que recoger 'todo'): la sobrecarga solo frena. Mismo candado del taller que las de arriba.
# Devuelve cuantos se movieron.
func mover_monton_material(modelo: MaterialItem, a_casa: bool, cuantos: int = -1) -> int:
	if modelo == null or not Net.hogar.tengo_taller():
		return 0
	var movidos: int = 0
	var origen: Monton = Game.bolsa if a_casa else Game.baul
	var destino: Monton = Game.baul if a_casa else Game.bolsa
	var hay: int = origen.cantidad_de(modelo)
	movidos = origen.quitar(modelo, hay if cuantos < 0 else mini(hay, cuantos))
	destino.anadir(modelo, movidos)
	return movidos


# La clave con la que se APILAN los materiales en una rejilla. El TAMAÑO entra: dos peces de la misma
# especie con tallas distintas no son el mismo objeto (ver inventory_menu._clave_item, que es la misma
# cuenta y tiene que seguir siendolo).
func clave_monton(m: MaterialItem) -> String:
	return Monton.clave_de(m)   # la misma que el baul contado (talla a 0,1 cm): rejilla, venta y baul cuentan igual
